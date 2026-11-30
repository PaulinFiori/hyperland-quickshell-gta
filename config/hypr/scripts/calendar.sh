#!/usr/bin/env bash
# ============================================================
# SCRIPT DE ABERTURA DO CALENDÁRIO MAXIMIZADO
# ============================================================

# 1. Se o GNOME Calendar estiver instalado
if command -v gnome-calendar >/dev/null 2>&1; then
    # Se já estiver aberto, focar ou alternar
    if pidof gnome-calendar >/dev/null 2>&1; then
        hyprctl dispatch focuswindow "class:^(org.gnome.Calendar|gnome-calendar)$"
    else
        env XDG_CURRENT_DESKTOP=GNOME gnome-calendar &
    fi
    exit 0
fi

# 2. Fallback: Se o usuário ainda não tiver instalado o gnome-calendar
if command -v notify-send >/dev/null 2>&1; then
    notify-send -a "Calendário" -u normal \
        "📅 Calendário" \
        "Para abrir o GNOME Calendar, instale com: sudo apt install -y gnome-calendar"
fi

# Abrir visualizador de calendário no terminal Kitty maximizado
kitty --class sys-calendar -e sh -c 'cal -y; echo ""; echo "Pressione Enter para fechar..."; read'

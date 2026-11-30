#!/usr/bin/env bash
# ============================================================
# SCRIPT DE APLICAÇÃO DE TEMA GTK, ÍCONES, CURSOR E FONTES
# ============================================================

THEME="Yaru-magenta-dark"
ICONS="Yaru-magenta-dark"
FONT="Ubuntu 11"
CURSOR="Bibata-Modern-Classic"
CURSOR_SIZE="24"

# 1. Configurar GSettings (GNOME / GTK3 / GTK4 / Libadwaita)
gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null
gsettings set org.gnome.desktop.interface gtk-theme "$THEME" 2>/dev/null
gsettings set org.gnome.desktop.interface icon-theme "$ICONS" 2>/dev/null
gsettings set org.gnome.desktop.interface font-name "$FONT" 2>/dev/null
gsettings set org.gnome.desktop.interface cursor-theme "$CURSOR" 2>/dev/null
gsettings set org.gnome.desktop.interface cursor-size "$CURSOR_SIZE" 2>/dev/null

# 2. Configurar DConf diretamente para compatibilidade total com portais XDG
dconf write /org/gnome/desktop/interface/color-scheme "'prefer-dark'" 2>/dev/null
dconf write /org/gnome/desktop/interface/gtk-theme "'$THEME'" 2>/dev/null
dconf write /org/gnome/desktop/interface/icon-theme "'$ICONS'" 2>/dev/null
dconf write /org/gnome/desktop/interface/cursor-theme "'$CURSOR'" 2>/dev/null

# 3. Aplicar cursor no Hyprland em tempo real
hyprctl setcursor "$CURSOR" "$CURSOR_SIZE" 2>/dev/null || true

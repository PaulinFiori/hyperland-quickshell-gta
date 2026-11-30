#!/usr/bin/env bash
# ============================================================
# SCRATCHPAD FLUTUANTE (TERMINAL DE ACESSO RÁPIDO)
# ============================================================

# Se o terminal do scratchpad não estiver rodando, inicia de forma oculta
if ! pgrep -f "kitty --class quick-scratchpad" >/dev/null 2>&1; then
    hyprctl dispatch exec "[workspace special:scratchpad silent] kitty --class quick-scratchpad"
    sleep 0.25
fi

# Alterna visibilidade da área de trabalho especial
hyprctl dispatch togglespecialworkspace scratchpad


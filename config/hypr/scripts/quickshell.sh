#!/usr/bin/env bash
# ============================================================
# GERENCIAMENTO E CONTROLE DO QUICKSHELL
# ============================================================

ACTION="${1:-restart}"

case "$ACTION" in
    toggle-launcher)
        if pgrep -x quickshell >/dev/null 2>&1; then
            quickshell ipc call launcher toggle 2>/dev/null || true
        else
            pkill -x wofi 2>/dev/null || wofi --show drun
        fi
        ;;
    restart)
        pkill -x quickshell 2>/dev/null || true
        pkill -x mako 2>/dev/null || true
        sleep 0.2
        hyprctl dispatch exec quickshell
        sleep 1.2
        notify-send "🚀 Quickshell" "Ambiente reiniciado com sucesso!" -t 3000 2>/dev/null || true
        ;;
    *)
        echo "Uso: $0 {toggle-launcher|restart}"
        exit 1
        ;;
esac

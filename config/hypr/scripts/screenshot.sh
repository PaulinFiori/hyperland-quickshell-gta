#!/usr/bin/env bash
# ============================================================
# SCRIPT DE CAPTURA DE TELA (CYBERPUNK SCREENSHOT)
# ============================================================

DIR="$HOME/Pictures/Screenshots"
mkdir -p "$DIR"

TIME=$(date +'%Y%m%d_%H%M%S')
FILE="$DIR/Screenshot_${TIME}.png"

case "$1" in
    full)
        # Tela inteira
        grim "$FILE"
        if [ -f "$FILE" ]; then
            wl-copy < "$FILE"
            notify-send -i "$FILE" "📸 Screenshot Completa" "Salva em ~/Pictures/Screenshots e copiada para o clipboard!"
        fi
        ;;

    region)
        # Se já houver um slurp preso em execução, encerra antes de iniciar outro
        if pgrep -x slurp >/dev/null 2>&1; then
            pkill -x slurp 2>/dev/null || true
            sleep 0.1
        fi
        # Fecha popups do Quickshell para não atrapalharem a seleção do cursor
        quickshell ipc call launcher close 2>/dev/null || true
        quickshell ipc call dashboard close 2>/dev/null || true
        quickshell ipc call volume close 2>/dev/null || true
        quickshell ipc call notifications close 2>/dev/null || true
        sleep 0.15

        # Seleção de região com borda neon e interior 100% transparente
        GEOM=$(slurp -d -b "#00000044" -c "#ff003cff" -s "#00000000" -w 2)
        if [ -n "$GEOM" ]; then
            sleep 0.1
            grim -g "$GEOM" "$FILE"
            if [ -f "$FILE" ]; then
                wl-copy < "$FILE"
                notify-send -a "Screenshot" -i "$FILE" "✂️ Região Capturada" "Salva em ~/Pictures/Screenshots e copiada para o clipboard!"
            fi
        fi
        ;;

    window)
        # Janela ativa
        GEOM=$(hyprctl activewindow -j | jq -r '"\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"')
        if [ -n "$GEOM" ] && [ "$GEOM" != "null,null nullxnull" ]; then
            grim -g "$GEOM" "$FILE"
            if [ -f "$FILE" ]; then
                wl-copy < "$FILE"
                notify-send -i "$FILE" "🪟 Janela Capturada" "Salva em ~/Pictures/Screenshots e copiada para o clipboard!"
            fi
        fi
        ;;

    *)
        echo "Uso: $0 {full|region|window}"
        exit 1
        ;;
esac

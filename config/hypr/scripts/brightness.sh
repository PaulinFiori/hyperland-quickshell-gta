#!/usr/bin/env bash
# ============================================================
# CONTROLE DE BRILHO COM OSD CYBERPUNK (BRIGHTNESSCTL)
# ============================================================

ACTION="$1"

case "$ACTION" in
    up)
        brightnessctl set 5%+ >/dev/null 2>&1
        ;;
    down)
        brightnessctl set 5%- >/dev/null 2>&1
        ;;
esac

# Obter porcentagem de brilho atual
BRI_PERCENT=$(brightnessctl info 2>/dev/null | grep -oP '\(\K[0-9]+(?=%\))' | head -n 1)

# Se não houver backlight integrado, encerrar silenciosamente
[ -z "$BRI_PERCENT" ] && exit 0

# Usar OSD nativo do Quickshell se ativo
if pgrep -x quickshell >/dev/null 2>&1; then
    quickshell ipc call osd display brightness "$BRI_PERCENT" false 2>/dev/null && exit 0
fi

# Gerar barra de progresso visual
TOTAL_BARS=15
FILLED_BARS=$(( BRI_PERCENT * TOTAL_BARS / 100 ))
[ "$FILLED_BARS" -gt "$TOTAL_BARS" ] && FILLED_BARS=$TOTAL_BARS
EMPTY_BARS=$(( TOTAL_BARS - FILLED_BARS ))

BAR=""
for ((i=0; i<FILLED_BARS; i++)); do BAR="${BAR}━"; done
for ((i=0; i<EMPTY_BARS; i++)); do BAR="${BAR}─"; done

# Escolher ícone
if [ "$BRI_PERCENT" -ge 70 ]; then
    ICON="☀️"
elif [ "$BRI_PERCENT" -ge 30 ]; then
    ICON="🌤️"
else
    ICON="🌙"
fi

notify-send \
    -a "OSD" \
    -h string:x-canonical-private-synchronous:osd_brightness \
    -h int:value:"$BRI_PERCENT" \
    -t 1200 \
    "$ICON Brilho da Tela" \
    "$BAR  ${BRI_PERCENT}%"

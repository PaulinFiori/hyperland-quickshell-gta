#!/usr/bin/env bash
# ============================================================
# CONTROLE DE VOLUME COM OSD CYBERPUNK (PIPEWIRE / WIREPLUMBER)
# ============================================================

ACTION="$1"

case "$ACTION" in
    up)
        wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%+
        ;;
    down)
        wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-
        ;;
    mute)
        wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle
        ;;
    mic-mute)
        wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle
        ;;
esac

# Obter informações atuais do sink
VOL_INFO=$(wpctl get-volume @DEFAULT_AUDIO_SINK@)
IS_MUTED=$(echo "$VOL_INFO" | grep -i "MUTED")
VOL_NUM=$(echo "$VOL_INFO" | awk '{print $2}')
VOL_PERCENT=$(echo "$VOL_NUM * 100" | bc | cut -d'.' -f1)
[ -z "$VOL_PERCENT" ] && VOL_PERCENT=0

# Usar OSD nativo do Quickshell se ativo (evita poluir o histórico de notificações)
if pgrep -x quickshell >/dev/null 2>&1; then
    if [ -n "$IS_MUTED" ]; then
        quickshell ipc call osd display volume "$VOL_PERCENT" true 2>/dev/null && exit 0
    else
        quickshell ipc call osd display volume "$VOL_PERCENT" false 2>/dev/null && exit 0
    fi
fi

if [ -n "$IS_MUTED" ]; then
    notify-send \
        -a "OSD" \
        -h string:x-canonical-private-synchronous:osd_volume \
        -h int:value:0 \
        -t 1200 \
        "🔇 Áudio Mutado" \
        "Pressione Mute para reativar o som"
    exit 0
fi

# Gerar barra de progresso visual
TOTAL_BARS=15
FILLED_BARS=$(( VOL_PERCENT * TOTAL_BARS / 100 ))
[ "$FILLED_BARS" -gt "$TOTAL_BARS" ] && FILLED_BARS=$TOTAL_BARS
EMPTY_BARS=$(( TOTAL_BARS - FILLED_BARS ))

BAR=""
for ((i=0; i<FILLED_BARS; i++)); do BAR="${BAR}━"; done
for ((i=0; i<EMPTY_BARS; i++)); do BAR="${BAR}─"; done

# Escolher ícone apropriado
if [ "$VOL_PERCENT" -ge 70 ]; then
    ICON="🔊"
elif [ "$VOL_PERCENT" -ge 30 ]; then
    ICON="🔉"
else
    ICON="🔈"
fi

notify-send \
    -a "OSD" \
    -h string:x-canonical-private-synchronous:osd_volume \
    -h int:value:"$VOL_PERCENT" \
    -t 1200 \
    "$ICON Volume" \
    "$BAR  ${VOL_PERCENT}%"

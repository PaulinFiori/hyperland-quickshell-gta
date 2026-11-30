#!/usr/bin/env bash
# ============================================================
# SCRIPT DE BLOQUEIO VICE CITY (QUICKSHELL ANIMADO + HYPRLOCK FAILSAFE)
# ============================================================

# Usa WlSessionLock + PAM nativo do Quickshell (com animação Miami estável sem GStreamer)
if pgrep -x quickshell >/dev/null 2>&1; then
    if quickshell ipc call lock lock 2>/dev/null; then
        exit 0
    fi
fi

# Failsafe automático de segurança caso o Quickshell não esteja ativo
pidof hyprlock >/dev/null 2>&1 || exec hyprlock

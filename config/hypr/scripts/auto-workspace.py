#!/usr/bin/env python3
# ============================================================
# AUTO WORKSPACE DAEMON - 1 APLICATIVO POR WORKSPACE (NÍVEL 2)
# Garante que cada aplicativo novo receba um workspace exclusivo
# e seja aberto maximizado (fullscreen 1) automaticamente.
# ============================================================

import os
import sys
import json
import time
import socket
import subprocess

IGNORE_CLASSES = {
    'cyberlock',
    'com.cyberpunk.cyberlock',
    'wofi',
    'rofi',
    'pavucontrol',
    'blueman-manager',
    'mako',
    'xdg-desktop-portal-gtk',
    'xdg-desktop-portal-hyprland',
    'polkit-gnome-authentication-agent-1',
    'pinentry',
    'pinentry-gtk-2',
    'nm-connection-editor',
    'cyber-briefing-modal',
    'com.sontech.briefing'
}

HDMI_CANDIDATES = [1, 2, 3, 4, 5, 6, 7, 8]
DP_CANDIDATES = [9, 10, 11, 12, 13, 14, 15, 16]

def run_hyprctl(args):
    try:
        r = subprocess.run(['hyprctl'] + args, capture_output=True, text=True, check=True)
        return r.stdout
    except Exception as e:
        sys.stderr.write(f"hyprctl error {args}: {e}\n")
        return ""

def get_clients():
    try:
        out = run_hyprctl(['clients', '-j'])
        return json.loads(out)
    except:
        return []

def get_monitors():
    try:
        out = run_hyprctl(['monitors', '-j'])
        return json.loads(out)
    except:
        return []

def handle_open_window(addr):
    # Aguarda o compositor registrar os dados completos da janela
    time.sleep(0.08)

    clients = get_clients()
    target_client = None
    for c in clients:
        if c.get('address') == addr:
            target_client = c
            break

    if not target_client:
        return

    # Se for janela flutuante (diálogo de arquivo, popup, etc.), mantém flutuando no workspace atual
    if target_client.get('floating', False):
        return

    cls = target_client.get('class', '').lower()
    if cls in IGNORE_CLASSES or any(cls.startswith(ign) for ign in ['xdg-desktop-portal', 'polkit']):
        return

    cur_ws_id = target_client.get('workspace', {}).get('id')
    if cur_ws_id is None or cur_ws_id < 0:
        return

    # Contar janelas tiled no workspace em que a janela abriu
    ws_clients = [c for c in clients if c.get('workspace', {}).get('id') == cur_ws_id and not c.get('floating')]

    if len(ws_clients) <= 1:
        # É a única janela deste workspace! Mantém aqui e garante fullscreen 1
        if target_client.get('fullscreen') != 1:
            run_hyprctl(['dispatch', 'fullscreen', '1'])
        return

    # Já existe outro app neste workspace! Alocar novo workspace exclusivo no MESMO monitor
    monitors = get_monitors()
    target_mon_name = None

    # 1. Prioridade absoluta: identificar o monitor pelo próprio workspace onde o app abriu
    if cur_ws_id in DP_CANDIDATES:
        target_mon_name = 'DP-1'
    elif cur_ws_id in HDMI_CANDIDATES:
        target_mon_name = 'HDMI-A-1'

    # 2. Fallback: identificar pelo ID do monitor reportado pelo Hyprland na janela
    if not target_mon_name:
        client_mon_id = target_client.get('monitor')
        for m in monitors:
            if m.get('id') == client_mon_id:
                target_mon_name = m.get('name')
                break

    # 3. Fallback final: monitor com foco atual
    if not target_mon_name:
        for m in monitors:
            if m.get('focused'):
                target_mon_name = m.get('name')
                break

    if not target_mon_name:
        target_mon_name = 'HDMI-A-1'

    # Identificar quais workspaces já têm alguma janela
    occupied_ws = set()
    for c in clients:
        if not c.get('floating') and c.get('address') != addr:
            occupied_ws.add(c.get('workspace', {}).get('id'))

    candidates = DP_CANDIDATES if target_mon_name == 'DP-1' else HDMI_CANDIDATES
    new_ws = None
    for cand in candidates:
        if cand not in occupied_ws:
            new_ws = cand
            break

    if new_ws is None:
        new_ws = max(candidates) + 1

    # Mover a nova janela para o workspace exclusivo, focar nela e maximizar
    run_hyprctl(['dispatch', 'movetoworkspace', f"{new_ws},address:{addr}"])
    run_hyprctl(['dispatch', 'workspace', str(new_ws)])
    run_hyprctl(['dispatch', 'focuswindow', f"address:{addr}"])
    time.sleep(0.04)
    run_hyprctl(['dispatch', 'fullscreen', '1'])

def main():
    xdg_runtime = os.environ.get('XDG_RUNTIME_DIR')
    his = os.environ.get('HYPRLAND_INSTANCE_SIGNATURE')
    if not xdg_runtime or not his:
        sys.stderr.write("Variáveis do Hyprland não encontradas.\n")
        sys.exit(1)

    sock_path = os.path.join(xdg_runtime, 'hypr', his, '.socket2.sock')
    if not os.path.exists(sock_path):
        sys.stderr.write(f"Socket não encontrado: {sock_path}\n")
        sys.exit(1)

    while True:
        try:
            s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            s.connect(sock_path)
            f = s.makefile('r', encoding='utf-8')
            for line in f:
                line = line.strip()
                if not line:
                    continue
                if line.startswith('openwindow>>'):
                    parts = line[12:].split(',', 3)
                    if parts:
                        addr = '0x' + parts[0] if not parts[0].startswith('0x') else parts[0]
                        handle_open_window(addr)
        except Exception as e:
            time.sleep(1)

if __name__ == '__main__':
    main()

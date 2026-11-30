#!/usr/bin/env python3
# ============================================================
# CYCLE WORKSPACE - ALT+TAB ENTRE WORKSPACES OCUPADOS
# Cicla suavemente apenas pelos workspaces que possuem janelas abertas.
# ============================================================

import sys
import json
import subprocess

def run_hyprctl(args):
    try:
        r = subprocess.run(['hyprctl'] + args, capture_output=True, text=True, check=True)
        return json.loads(r.stdout)
    except Exception:
        return []

def main():
    direction = 1
    scope_all = False

    for arg in sys.argv[1:]:
        if arg in ('prev', 'previous', '-1'):
            direction = -1
        elif arg in ('next', '+1'):
            direction = 1
        elif arg in ('--all', '-a'):
            scope_all = True

    try:
        monitors = run_hyprctl(['monitors', '-j'])
        if not monitors:
            sys.exit(0)

        active_mon = next((m for m in monitors if m.get('focused')), monitors[0])
        curr_ws = active_mon.get('activeWorkspace', {}).get('id', 1)

        workspaces = run_hyprctl(['workspaces', '-j'])
        if not workspaces:
            sys.exit(0)

        if scope_all:
            # Todos os workspaces ocupados (ambos os monitores)
            occupied = sorted(list(set(
                w['id'] for w in workspaces 
                if w.get('windows', 0) > 0 and w.get('id', 0) > 0
            )))
        else:
            # Apenas os workspaces ocupados no monitor atualmente em foco
            occupied = sorted(list(set(
                w['id'] for w in workspaces 
                if w.get('monitor') == active_mon.get('name') 
                and w.get('windows', 0) > 0 
                and w.get('id', 0) > 0
            )))

        # Se não houver outros workspaces ocupados no monitor atual, tentar todos os ocupados
        if len(occupied) <= 1 and not scope_all:
            all_occupied = sorted(list(set(
                w['id'] for w in workspaces 
                if w.get('windows', 0) > 0 and w.get('id', 0) > 0
            )))
            if len(all_occupied) > 1:
                occupied = all_occupied

        if not occupied:
            sys.exit(0)

        if curr_ws in occupied:
            curr_idx = occupied.index(curr_ws)
            next_idx = (curr_idx + direction) % len(occupied)
            target_ws = occupied[next_idx]
        else:
            target_ws = occupied[0]

        if target_ws != curr_ws:
            subprocess.run(['hyprctl', 'dispatch', 'workspace', str(target_ws)], stdout=subprocess.DEVNULL)
            
            # Focar a janela principal do workspace de destino
            clients = run_hyprctl(['clients', '-j'])
            ws_clients = [c for c in clients if c.get('workspace', {}).get('id') == target_ws and c.get('mapped')]
            if ws_clients:
                # Priorizar janela com menor focusHistoryID (última focada)
                ws_clients.sort(key=lambda x: x.get('focusHistoryID', 999))
                target_addr = ws_clients[0].get('address')
                if target_addr:
                    subprocess.run(['hyprctl', 'dispatch', 'focuswindow', f'address:{target_addr}'], stdout=subprocess.DEVNULL)

    except Exception:
        pass

if __name__ == '__main__':
    main()


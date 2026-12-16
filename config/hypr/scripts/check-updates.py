#!/usr/bin/env python3
"""
Lista atualizações pendentes (APT, Snap e Antigravity App) sem precisar de sudo.
Retorna JSON estruturado para o painel UpdatesPopup.qml do Quickshell.
"""

import json
import os
import re
import subprocess
import urllib.request
from datetime import datetime

CRITICAL_PATTERNS = (
    "linux-image",
    "linux-headers",
    "linux-modules",
    "linux-firmware",
    "linux-generic",
    "mesa",
    "libgl",
    "amdgpu",
    "libdrm",
    "hyprland",
    "xwayland",
    "systemd",
    "grub",
)


def is_critical(name: str) -> bool:
    low = name.lower()
    return any(p in low for p in CRITICAL_PATTERNS)


def check_apt():
    items = []
    try:
        proc = subprocess.run(
            ["apt", "list", "--upgradable"],
            capture_output=True,
            text=True,
            timeout=12,
            env={**os.environ, "LC_ALL": "C"},
        )
        # Format: pkg/repo new_ver arch [upgradable from: old_ver]
        pattern = re.compile(
            r"^([^/\s]+)/(\S+)\s+(\S+)\s+\S+\s+\[upgradable from:\s+([^\]]+)\]"
        )
        for line in proc.stdout.splitlines():
            m = pattern.match(line.strip())
            if not m:
                continue
            name, repo, new_ver, old_ver = m.groups()
            items.append(
                {
                    "name": name,
                    "source": "apt",
                    "sourceLabel": "APT",
                    "oldVer": old_ver.strip(),
                    "newVer": new_ver.strip(),
                    "repo": repo.split(",")[0],
                    "critical": is_critical(name),
                }
            )
    except Exception:
        pass
    return items


def check_snap():
    items = []
    try:
        proc = subprocess.run(
            ["snap", "refresh", "--list"],
            capture_output=True,
            text=True,
            timeout=10,
            env={**os.environ, "LC_ALL": "C"},
        )
        lines = [l.strip() for l in proc.stdout.splitlines() if l.strip()]
        if len(lines) <= 1:
            return items
        # Skip header: Name  Version  Rev  Size  Publisher  Notes
        for line in lines[1:]:
            parts = line.split()
            if len(parts) < 3:
                continue
            name = parts[0]
            new_ver = parts[1]
            rev = parts[2]
            size = parts[3] if len(parts) > 3 else ""
            items.append(
                {
                    "name": name,
                    "source": "snap",
                    "sourceLabel": "SNAP",
                    "oldVer": f"rev {rev}",
                    "newVer": new_ver,
                    "repo": size,
                    "critical": False,
                }
            )
    except Exception:
        pass
    return items


def check_antigravity_app():
    items = []
    yml_path = os.path.expanduser(
        "~/.local/share/antigravity-app/resources/app-update.yml"
    )
    if not os.path.isfile(yml_path):
        return items

    installed_ver = ""
    try:
        with open(yml_path, "r", encoding="utf-8", errors="ignore") as f:
            content = f.read()
        m = re.search(r"antigravity-hub/([0-9]+\.[0-9]+\.[0-9]+)", content)
        if m:
            installed_ver = m.group(1)
    except Exception:
        return items

    if not installed_ver:
        return items

    try:
        req = urllib.request.Request(
            "https://antigravity.google/api/releases.json",
            headers={"User-Agent": "vice-city-updater/1.0"},
        )
        with urllib.request.urlopen(req, timeout=3.5) as resp:
            data = json.loads(resp.read().decode("utf-8"))
        latest_ver = data.get("latest", {}).get("hub", {}).get("version", "")
        if latest_ver and latest_ver != installed_ver:
            items.append(
                {
                    "name": "Antigravity App (2.0)",
                    "source": "app",
                    "sourceLabel": "APP",
                    "oldVer": installed_ver,
                    "newVer": latest_ver,
                    "repo": "antigravity.google",
                    "critical": False,
                }
            )
    except Exception:
        pass
    return items


def main():
    apt_items = check_apt()
    snap_items = check_snap()
    app_items = check_antigravity_app()

    # Ordena: críticos primeiro, depois apps, snap e apt alfabeticamente
    all_items = apt_items + snap_items + app_items
    all_items.sort(key=lambda x: (not x["critical"], x["source"] != "app", x["name"].lower()))

    result = {
        "items": all_items,
        "counts": {
            "total": len(all_items),
            "apt": len(apt_items),
            "snap": len(snap_items),
            "apps": len(app_items),
            "critical": sum(1 for x in all_items if x["critical"]),
        },
        "checkedAt": datetime.now().strftime("%H:%M:%S"),
    }
    print(json.dumps(result, ensure_ascii=False))


if __name__ == "__main__":
    main()

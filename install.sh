#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$HOME/.config/backup-vice-city-$(date +%Y%m%d_%H%M%S)"

echo "==> Criando backup das configurações existentes em $BACKUP_DIR..."
mkdir -p "$BACKUP_DIR"
for dir in quickshell hypr kitty gtk-4.0; do
    if [ -d "$HOME/.config/$dir" ]; then
        cp -a "$HOME/.config/$dir" "$BACKUP_DIR/"
    fi
done

echo "==> Copiando configurações GTA VI / Vice City..."
mkdir -p "$HOME/.config/quickshell" "$HOME/.config/hypr" "$HOME/.config/kitty" "$HOME/.config/gtk-4.0" \
         "$HOME/Pictures/Wallpapers" "$HOME/Pictures/Lockscreens"

cp -a "$REPO_DIR/config/quickshell/." "$HOME/.config/quickshell/"
cp -a "$REPO_DIR/config/hypr/." "$HOME/.config/hypr/"
cp -a "$REPO_DIR/config/kitty/." "$HOME/.config/kitty/"
cp -a "$REPO_DIR/config/gtk-4.0/." "$HOME/.config/gtk-4.0/"
cp -a "$REPO_DIR/wallpapers/." "$HOME/Pictures/Wallpapers/"
cp -a "$REPO_DIR/lockscreen/miami-lock.gif" "$HOME/Pictures/Lockscreens/miami-lock.gif"

ln -sfn "$HOME/Pictures/Lockscreens/miami-lock.gif" "$HOME/.config/hypr/current-lockscreen"
ln -sfn "$HOME/Pictures/Wallpapers/vice-ocean-drive-sunset.jpg" "$HOME/.config/hypr/current-wallpaper"

if [ "$HOME" != "/home/paulo" ]; then
    echo "==> Ajustando caminhos de usuário para $HOME..."
    find "$HOME/.config/quickshell" "$HOME/.config/hypr" -type f \
        \( -name "*.qml" -o -name "*.conf" -o -name "*.sh" -o -name "*.py" \) \
        -exec sed -i "s|/home/paulo|$HOME|g" {} +
fi

chmod +x "$HOME/.config/hypr/scripts/"*.sh "$HOME/.config/hypr/scripts/"*.py 2>/dev/null || true

echo ""
echo "✅ Instalação concluída! Reinicie o Hyprland/Quickshell para aplicar."
echo "👉 Opcional (tela de login GDM3 Vice City): sudo ~/.config/hypr/scripts/gdm-vice-city.sh"

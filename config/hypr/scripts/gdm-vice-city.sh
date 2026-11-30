#!/usr/bin/env bash
set -euo pipefail

if [ "$EUID" -ne 0 ]; then
    echo "Execute com sudo: sudo $0 [--restore]"
    exit 1
fi

ORIG_GRES="/usr/share/gnome-shell/theme/Yaru/gnome-shell-theme.gresource"
CUSTOM_GRES="/usr/share/gnome-shell/theme/vice-city-gdm.gresource"
BG_SRC="/home/paulo/Pictures/Wallpapers/vice-ocean-drive-sunset.jpg"
AVATAR_SRC="/home/paulo/.config/quickshell/assets/vice-avatar.png"

if [ "${1:-}" = "--restore" ]; then
    echo "==> Restaurando tema padrão Yaru do GDM3..."
    update-alternatives --remove gdm-theme.gresource "$CUSTOM_GRES" 2>/dev/null || true
    update-alternatives --auto gdm-theme.gresource
    rm -f "$CUSTOM_GRES"
    echo "✅ GDM3 restaurado para o tema original do Ubuntu!"
    exit 0
fi

if [ ! -f "$ORIG_GRES" ]; then
    echo "Erro: $ORIG_GRES não encontrado."
    exit 1
fi

WORKDIR="$(mktemp -d /tmp/gdm-vice-build.XXXXXX)"
trap 'rm -rf "$WORKDIR"' EXIT

echo "==> 1. Extraindo tema original do GDM3 (sem modificar o original)..."
PREFIX="/org/gnome/shell/theme"
XML="$WORKDIR/vice-city-gdm.gresource.xml"

cat <<EOF > "$XML"
<?xml version="1.0" encoding="UTF-8"?>
<gresources>
  <gresource prefix="$PREFIX">
EOF

for r in $(gresource list "$ORIG_GRES"); do
    rel="${r#$PREFIX/}"
    dest="$WORKDIR/$rel"
    mkdir -p "$(dirname "$dest")"
    gresource extract "$ORIG_GRES" "$r" > "$dest"
    echo "    <file>$rel</file>" >> "$XML"
done

echo "==> 2. Adicionando wallpaper Vice City (1920x1080 exato por monitor) e estilização neon..."
python3 -c "
from PIL import Image
im = Image.open('$BG_SRC').convert('RGB')
# Crop central exato 16:9 e resize para 1920x1080
tw, th = 1920, 1080
scale = max(tw / im.width, th / im.height)
nw, nh = int(im.width * scale), int(im.height * scale)
im = im.resize((nw, nh), Image.LANCZOS)
left = (nw - tw) // 2
top = (nh - th) // 2
im.crop((left, top, left + tw, top + th)).save('$WORKDIR/vice-bg.jpg', quality=94)
"
echo "    <file>vice-bg.jpg</file>" >> "$XML"

cat <<'EOF' >> "$XML"
  </gresource>
</gresources>
EOF

VICE_CSS='
/* === GTA VI // VICE CITY GDM3 OVERRIDE === */
#lockDialogGroup {
    background-color: #0e0a18;
    background-image: url("resource:///org/gnome/shell/theme/vice-bg.jpg");
    background-size: 1920px 1080px;
    background-repeat: repeat-x;
    background-position: 0 0;
}

.login-dialog {
    background-color: transparent;
}

.login-dialog-user-list-item,
.login-dialog-prompt-layout {
    background-color: rgba(14, 10, 24, 0.78);
    border: 2px solid #FF4D8D;
    border-radius: 16px;
    padding: 18px 24px;
    box-shadow: 0 8px 32px rgba(0, 0, 0, 0.75);
}

.login-dialog-user-list-item:hover,
.login-dialog-user-list-item:focus {
    background-color: rgba(24, 14, 42, 0.88);
    border-color: #00F0FF;
}

.login-dialog-prompt-entry {
    background-color: rgba(14, 10, 24, 0.90);
    color: #ffffff;
    border: 2px solid #FF4D8D;
    border-radius: 10px;
    padding: 8px 14px;
}

.login-dialog-prompt-entry:focus {
    border-color: #00F0FF;
    box-shadow: 0 0 10px rgba(0, 240, 255, 0.45);
}

.login-dialog-button,
.login-dialog .button {
    background-color: rgba(14, 10, 24, 0.82);
    border: 1px solid #FF4D8D;
    color: #ffffff;
    border-radius: 10px;
}

.login-dialog-button:hover,
.login-dialog-button:focus {
    background-color: rgba(255, 77, 141, 0.35);
    border-color: #00F0FF;
}
'

for css_file in "$WORKDIR/gdm.css" "$WORKDIR/Yaru/gnome-shell.css" "$WORKDIR/Yaru/gnome-shell-dark.css"; do
    if [ -f "$css_file" ]; then
        printf "%s\n" "$VICE_CSS" >> "$css_file"
    fi
done

echo "==> 3. Compilando $CUSTOM_GRES e registrando no update-alternatives..."
glib-compile-resources --sourcedir="$WORKDIR" --target="$CUSTOM_GRES" "$XML"
chmod 644 "$CUSTOM_GRES"

update-alternatives --install /usr/share/gnome-shell/gdm-theme.gresource gdm-theme.gresource "$CUSTOM_GRES" 20
update-alternatives --set gdm-theme.gresource "$CUSTOM_GRES"

echo "==> 4. Aplicando avatar GTA VI do usuário paulo no AccountsService..."
if [ -f "$AVATAR_SRC" ]; then
    mkdir -p /var/lib/AccountsService/icons /var/lib/AccountsService/users
    cp "$AVATAR_SRC" /var/lib/AccountsService/icons/paulo
    chmod 644 /var/lib/AccountsService/icons/paulo
    if [ -f /var/lib/AccountsService/users/paulo ]; then
        if grep -q "^Icon=" /var/lib/AccountsService/users/paulo; then
            sed -i 's|^Icon=.*|Icon=/var/lib/AccountsService/icons/paulo|' /var/lib/AccountsService/users/paulo
        else
            printf "\nIcon=/var/lib/AccountsService/icons/paulo\n" >> /var/lib/AccountsService/users/paulo
        fi
    else
        printf "[User]\nIcon=/var/lib/AccountsService/icons/paulo\nSystemAccount=false\n" > /var/lib/AccountsService/users/paulo
    fi
fi

echo ""
echo "✅ Tema Vice City aplicado no GDM3 com segurança!"
echo "👉 O tema original do Ubuntu foi preservado intacto."
echo "👉 Se quiser voltar ao original a qualquer momento: sudo $0 --restore"

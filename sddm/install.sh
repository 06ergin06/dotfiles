#!/bin/bash
# Glyph SDDM temasını kurar ve SDDM'i bu temaya geçirir.
# Geri almak için: yedek dizinindeki theme.conf dosyasını
# /etc/sddm.conf.d/theme.conf üzerine kopyalayın.
set -euo pipefail

SRC="$(cd "$(dirname "$0")" && pwd)"
THEME="glyph"
DEST="/usr/share/sddm/themes/$THEME"
BACKUP="$HOME/backups/sddm-$(date +%Y%m%d-%H%M%S)"

echo "Glyph SDDM teması kuruluyor..."

sudo mkdir -p "$BACKUP"
if [ -f /etc/sddm.conf.d/theme.conf ]; then
    sudo cp -a /etc/sddm.conf.d/theme.conf "$BACKUP/theme.conf"
fi
if [ -d "$DEST" ]; then
    sudo cp -a "$DEST" "$BACKUP/glyph-eski"
fi

sudo rm -rf "$DEST"
sudo install -d -m 755 "$DEST"
sudo install -m 644 \
    "$SRC/themes/glyph/Main.qml" \
    "$SRC/themes/glyph/theme.conf" \
    "$SRC/themes/glyph/metadata.desktop" \
    "$SRC/themes/glyph/background.png" \
    "$SRC/themes/glyph/angle-down.png" \
    "$DEST/"
sudo chmod -R a+rX "$DEST"

sudo tee /etc/sddm.conf.d/theme.conf >/dev/null <<'CONF'
[Theme]
Current=glyph
CursorTheme=Adwaita
Font=Noto Sans,10

[General]
HaltCommand=/usr/bin/systemctl poweroff
RebootCommand=/usr/bin/systemctl reboot

[Users]
MaximumUid=60000
MinimumUid=1000
CONF

echo
echo "Kuruldu. Yedek: $BACKUP"
echo "Önizleme: sddm-greeter --test-mode --theme $DEST"
echo "Uygulamak için oturumu kapatıp SDDM'i yeniden başlatın:"
echo "  sudo systemctl restart sddm"

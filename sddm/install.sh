#!/bin/bash
# Glyph SDDM temasını kurar ve SDDM'i bu temaya geçirir.
# Doğrudan (sudo ile) veya pkexec ile çalıştırılabilir.
# Geri almak için: yedek dizinindeki theme.conf dosyasını
# /etc/sddm.conf.d/theme.conf üzerine kopyalayın.
set -euo pipefail

SRC="$(cd "$(dirname "$0")" && pwd)"
THEME="glyph"
DEST="/usr/share/sddm/themes/$THEME"

if [ "$(id -u)" -eq 0 ]; then
    SUDO=()
    OWNER_UID="${PKEXEC_UID:-0}"
else
    SUDO=(sudo)
    OWNER_UID="$(id -u)"
fi

TARGET_HOME="$(getent passwd "$OWNER_UID" | cut -d: -f6 || true)"
if [ -z "$TARGET_HOME" ]; then
    TARGET_HOME="$HOME"
fi
BACKUP="$TARGET_HOME/backups/sddm-$(date +%Y%m%d-%H%M%S)"

echo "Glyph SDDM teması kuruluyor..."

"${SUDO[@]}" mkdir -p "$BACKUP"
if [ -f /etc/sddm.conf.d/theme.conf ]; then
    "${SUDO[@]}" cp -a /etc/sddm.conf.d/theme.conf "$BACKUP/theme.conf"
fi

"${SUDO[@]}" rm -rf "$DEST"
"${SUDO[@]}" install -d -m 755 "$DEST"
"${SUDO[@]}" cp -a "$SRC/themes/glyph/." "$DEST/"
"${SUDO[@]}" chown -R root:root "$DEST"
"${SUDO[@]}" chmod -R a+rX "$DEST"

"${SUDO[@]}" tee /etc/sddm.conf.d/theme.conf >/dev/null <<'CONF'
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

if [ "$(id -u)" -eq 0 ] && [ "$OWNER_UID" != "0" ]; then
    chown -R "$OWNER_UID:$OWNER_UID" "$BACKUP" 2>/dev/null || true
fi

echo
echo "Kuruldu. Yedek: $BACKUP"
echo "Önizleme: sddm-greeter --test-mode --theme $DEST"
echo "Uygulamak için oturumu kapatıp SDDM'i yeniden başlatın:"
echo "  sudo systemctl restart sddm"

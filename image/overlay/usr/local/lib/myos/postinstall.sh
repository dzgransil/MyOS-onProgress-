#!/bin/bash
# Post-install target configuration invoked by Calamares (or offline unit tests with ROOT_DIR).
set -euo pipefail

ROOT_DIR="${1:-/}"
ROOT_DIR="${ROOT_DIR%/}"

PASSWD_FILE="${ROOT_DIR}/etc/passwd"
[ -f "$PASSWD_FILE" ] || { echo "postinstall: missing $PASSWD_FILE" >&2; exit 1; }

TARGET_USER="$(awk -F: '$3 >= 1000 && $3 < 60000 && $1 != "nobody" { print $1; exit }' "$PASSWD_FILE")"
[ -n "$TARGET_USER" ] || { echo "postinstall: no target user (UID 1000..59999) in $PASSWD_FILE" >&2; exit 1; }

DROPIN_DIR="${ROOT_DIR}/etc/systemd/system/myos-wayland.service.d"
mkdir -p "$DROPIN_DIR"
cat > "${DROPIN_DIR}/10-user.conf" <<CONF
[Service]
User=${TARGET_USER}
CONF

rm -f "${ROOT_DIR}/etc/sudoers.d/casper"
ln -sf /run/systemd/resolve/stub-resolv.conf "${ROOT_DIR}/etc/resolv.conf"
mkdir -p "${ROOT_DIR}/var/lib/dbus"
ln -sf /etc/machine-id "${ROOT_DIR}/var/lib/dbus/machine-id"

printf 'installed_by=calamares\nuser=%s\n' "$TARGET_USER" > "${ROOT_DIR}/etc/myos-installed"
chmod 0644 "${ROOT_DIR}/etc/myos-installed" "${DROPIN_DIR}/10-user.conf"
echo "myos-postinstall: configured myos-wayland.service User=${TARGET_USER}"

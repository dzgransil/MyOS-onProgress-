#!/bin/bash
# Build the MyOS root filesystem with debootstrap. Must run as root, on a build host only.
# Never touches host disks/bootloader: everything happens under $BUILD_DIR/rootfs.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$ROOT/config/myos.conf"
BUILD_DIR="${BUILD_DIR:-$ROOT/build}"
RFS="$BUILD_DIR/rootfs"
[ "$(id -u)" -eq 0 ] || { echo "run as root (build host only)"; exit 1; }
export SOURCE_DATE_EPOCH

cleanup() { for m in dev/pts dev proc sys run; do umount -lf "$RFS/$m" 2>/dev/null || true; done; }
trap cleanup EXIT

mkdir -p "$BUILD_DIR"
if [ ! -f "$RFS/.debootstrap-done" ]; then
  rm -rf "$RFS"
  debootstrap --variant=minbase --components=main,universe \
    --include=ca-certificates,gnupg "$MYOS_BASE_SUITE" "$RFS" "$MYOS_MIRROR"
  touch "$RFS/.debootstrap-done"
fi

for m in dev dev/pts proc sys run; do mountpoint -q "$RFS/$m" || mount --bind "/$m" "$RFS/$m"; done

cat > "$RFS/etc/apt/sources.list" <<APT
deb $MYOS_MIRROR $MYOS_BASE_SUITE main universe
deb $MYOS_MIRROR $MYOS_BASE_SUITE-updates main universe
deb http://security.ubuntu.com/ubuntu $MYOS_BASE_SUITE-security main universe
APT
echo "$MYOS_HOSTNAME" > "$RFS/etc/hostname"
printf 'NAME="%s"\nPRETTY_NAME="%s %s (%s)"\nID=myos\nID_LIKE=ubuntu debian\nVERSION_ID="%s"\nHOME_URL="https://example.invalid/myos"\n' \
  "$MYOS_NAME" "$MYOS_NAME" "$MYOS_VERSION" "$MYOS_CODENAME" "$MYOS_VERSION" > "$RFS/etc/os-release"
# Note: /etc/os-release is a symlink to usr/lib on stock images; replace with real file
rm -f "$RFS/etc/os-release"; cp "$RFS/usr/lib/os-release" "$RFS/etc/os-release" 2>/dev/null || true
printf 'NAME="%s"\nPRETTY_NAME="%s %s (%s)"\nID=myos\nID_LIKE="ubuntu debian"\nVERSION_ID="%s"\n' \
  "$MYOS_NAME" "$MYOS_NAME" "$MYOS_VERSION" "$MYOS_CODENAME" "$MYOS_VERSION" > "$RFS/etc/os-release"

chroot "$RFS" /bin/bash -euxc '
export DEBIAN_FRONTEND=noninteractive
apt-get update
# Prevent services from starting inside the chroot
printf "#!/bin/sh\nexit 101\n" > /usr/sbin/policy-rc.d; chmod +x /usr/sbin/policy-rc.d
apt-get install -y --no-install-recommends \
  linux-image-generic linux-firmware casper initramfs-tools systemd-sysv systemd-resolved \
  udev dbus iproute2 iputils-ping pciutils usbutils kmod util-linux \
  netbase isc-dhcp-client less nano locales sudo
rm -f /usr/sbin/policy-rc.d
systemctl enable systemd-networkd systemd-resolved myos-selftest.service || true
ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
locale-gen en_US.UTF-8
apt-get clean; rm -rf /var/lib/apt/lists/*
'
# Overlay (our files) applied after packages so unit files exist when enabling
cp -a "$ROOT/image/overlay/." "$RFS/"
chroot "$RFS" systemctl enable myos-selftest.service systemd-networkd systemd-resolved
: > "$RFS/etc/machine-id"
cleanup; trap - EXIT
echo "rootfs OK: $(du -sh "$RFS" | cut -f1)"

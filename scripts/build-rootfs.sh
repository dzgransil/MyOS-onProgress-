#!/bin/bash
# Build or refresh the MyOS root filesystem (Ubuntu via debootstrap). Build host only.
# Everything happens under $BUILD_DIR/rootfs; host disks and bootloader are never touched.
#   build-rootfs.sh                full build (idempotent: resumes after debootstrap)
#   build-rootfs.sh --overlay-only re-apply image/overlay + unit enablement only (fast)
set -euo pipefail
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
myos_load_config
OVERLAY_ONLY=0; [ "${1:-}" = "--overlay-only" ] && OVERLAY_ONLY=1

need_root
need_tools debootstrap chroot findmnt
[ $OVERLAY_ONLY -eq 1 ] || need_space_gb "$(dirname "$BUILD_DIR")" 5
mkdir -p "$BUILD_DIR" "$OUT"

# Bind mounts are always released, on success, error, or Ctrl-C/TERM.
cleanup() { umount_tree "$RFS"; }
trap cleanup EXIT; trap 'exit 130' INT; trap 'exit 143' TERM

if [ $OVERLAY_ONLY -eq 0 ]; then
  if [ ! -f "$RFS/.debootstrap-done" ]; then
    [ -d "$RFS" ] && { umount_tree "$RFS"; rm -rf "${RFS:?}"; }   # only an incomplete rootfs is removed
    info "debootstrap $MYOS_BASE_SUITE (this downloads ~150 MB)"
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
  chroot "$RFS" /bin/bash -euxc '
    export DEBIAN_FRONTEND=noninteractive
    apt-get update
    printf "#!/bin/sh\nexit 101\n" > /usr/sbin/policy-rc.d; chmod +x /usr/sbin/policy-rc.d
    apt-get install -y --no-install-recommends \
      linux-image-generic linux-firmware casper initramfs-tools systemd-sysv systemd-resolved \
      udev dbus iproute2 iputils-ping pciutils usbutils kmod util-linux \
      netbase isc-dhcp-client less nano locales sudo \
      libgl1-mesa-dri libegl-mesa0 mesa-utils-bin vulkan-tools mesa-vulkan-drivers \
      kwin-wayland xwayland foot dbus-user-session libpam-systemd polkitd \
      pipewire pipewire-pulse wireplumber fonts-dejavu-core \
      qt6-wayland qt6-qpa-plugins qml6-module-qtqml qml6-module-qtqml-models \
      qml6-module-qtqml-workerscript qml6-module-qtquick qml6-module-qtquick-controls \
      qml6-module-qtquick-layouts qml6-module-qtquick-window \
      python3-pyqt6 python3-pyqt6.qtquick python3-pyqt6.qtqml \
      calamares qtwayland5 dosfstools btrfs-progs cryptsetup squashfs-tools efibootmgr \
      grub-pc-bin grub-efi-amd64-bin grub-efi-amd64-signed shim-signed \
      flatpak fuse3 libfuse2t64 xdg-desktop-portal xdg-desktop-portal-gtk desktop-file-utils mesa-utils
    rm -f /usr/sbin/policy-rc.d
    locale-gen en_US.UTF-8
    apt-get clean; rm -rf /var/lib/apt/lists/*'
  umount_tree "$RFS"
fi

[ -f "$RFS/.debootstrap-done" ] || die "no rootfs at $RFS; run without --overlay-only first"

# Compile & test privileged Rust D-Bus daemon (myos-sysd) on build host
CARGO_TARGET_DIR="$BUILD_DIR/cargo-target" "$(dirname "$0")/build-daemon.sh"
mkdir -p "$RFS/usr/local/bin"
install -m 0755 -o root -g root "$BUILD_DIR/cargo-target/release/myos-sysd" "$RFS/usr/local/bin/myos-sysd"

# Identity + overlay (always re-applied; cheap and idempotent)
echo "$MYOS_HOSTNAME" > "$RFS/etc/hostname"
rm -f "$RFS/etc/os-release"
printf 'NAME="%s"\nPRETTY_NAME="%s %s (%s)"\nID=myos\nID_LIKE="ubuntu debian"\nVERSION_ID="%s"\n' \
  "$MYOS_NAME" "$MYOS_NAME" "$MYOS_VERSION" "$MYOS_CODENAME" "$MYOS_VERSION" > "$RFS/etc/os-release"
cp -a --no-preserve=ownership "$ROOT/image/overlay/." "$RFS/"
while IFS= read -r rel; do
  target="$RFS/${rel#./}"
  if [ -e "$target" ] || [ -L "$target" ]; then
    chown -h root:root "$target"
    [ -L "$target" ] || chmod go-w "$target"
  fi
done < <(cd "$ROOT/image/overlay" && find .)
chmod 0755 "$RFS/usr/local/lib/myos/selftest.sh" "$RFS/usr/local/lib/myos/myos-session.sh" "$RFS/usr/local/lib/myos/postinstall.sh" "$RFS/usr/local/bin/myos-shell" "$RFS/usr/local/bin/myos-about" "$RFS/usr/local/bin/myos-control-center" "$RFS/usr/local/bin/myos-install" "$RFS/usr/local/bin/myos-appimage" "$RFS/usr/local/bin/myos-software"
chroot "$RFS" fc-cache -f >/dev/null 2>&1 || true
chroot "$RFS" update-desktop-database /usr/share/applications >/dev/null 2>&1 || true
chroot "$RFS" update-mime-database /usr/share/mime >/dev/null 2>&1 || true
ln -sf /run/systemd/resolve/stub-resolv.conf "$RFS/etc/resolv.conf"
# Enabling units without a running systemd: --root works on a plain directory.
systemctl --root="$RFS" enable systemd-networkd.service systemd-resolved.service myos-selftest.service myos-wayland.service myos-sysd.service >/dev/null
: > "$RFS/etc/machine-id"
# Share systemd's runtime-generated machine-id with D-Bus so every boot gets its own ID.
mkdir -p "$RFS/var/lib/dbus"
rm -f "$RFS/var/lib/dbus/machine-id"
ln -s /etc/machine-id "$RFS/var/lib/dbus/machine-id"
[ -L "$RFS/var/lib/dbus/machine-id" ] && [ "$(readlink "$RFS/var/lib/dbus/machine-id")" = "/etc/machine-id" ] \
  || die "failed to symlink $RFS/var/lib/dbus/machine-id -> /etc/machine-id"

# Static validation of our unit(s) against the real rootfs (catches typos, missing paths, cycles).
info "systemd-analyze verify (offline, against rootfs)"
systemd-analyze --root="$RFS" verify myos-selftest.service myos-wayland.service myos-sysd.service 2>&1 | grep -v "^$" || true
echo "rootfs OK: $(du -sh "$RFS" | cut -f1)"

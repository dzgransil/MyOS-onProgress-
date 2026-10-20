#!/bin/bash
# Turn build/rootfs into a hybrid BIOS+UEFI bootable ISO. Build host only; writes only under build/.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$ROOT/config/myos.conf"
BUILD_DIR="${BUILD_DIR:-$ROOT/build}"
RFS="$BUILD_DIR/rootfs"; STAGE="$BUILD_DIR/iso"; OUT="$BUILD_DIR/out"
export SOURCE_DATE_EPOCH
[ -d "$RFS" ] || { echo "run build-rootfs.sh first"; exit 1; }
rm -rf "$STAGE"; mkdir -p "$STAGE/casper" "$STAGE/boot/grub" "$OUT"

KERNEL=$(ls "$RFS"/boot/vmlinuz-* | sort -V | tail -1); VER=${KERNEL##*/vmlinuz-}
cp "$KERNEL" "$STAGE/casper/vmlinuz"
cp "$RFS/boot/initrd.img-$VER" "$STAGE/casper/initrd"

# Mountpoints must exist (empty) in the image; never exclude them as directories.
for d in proc sys dev run tmp; do mkdir -p "$RFS/$d"; done; chmod 1777 "$RFS/tmp"
if grep -q " $RFS/" /proc/mounts; then echo "ERROR: bind mounts still active under $RFS"; exit 1; fi
# devtmpfs/proc/sysfs are mounted over these at boot; ship them empty (drops debootstrap's static nodes)
for d in proc sys dev run; do find "${RFS:?}/$d" -mindepth 1 -delete; done
mksquashfs "$RFS" "$STAGE/casper/filesystem.squashfs" -comp "$MYOS_SQUASH_COMP" -noappend -quiet \
  -e boot/initrd.img* -e .debootstrap-done
echo "$MYOS_NAME $MYOS_VERSION" > "$STAGE/.disk_info"

cat > "$STAGE/boot/grub/grub.cfg" <<GRUB
set timeout=5
set default=0
serial --unit=0 --speed=115200
terminal_input console serial
terminal_output console serial
menuentry "$MYOS_NAME $MYOS_VERSION (live)" {
  linux /casper/vmlinuz boot=casper quiet splash ---
  initrd /casper/initrd
}
menuentry "$MYOS_NAME $MYOS_VERSION (live, serial console + self-test)" {
  linux /casper/vmlinuz boot=casper console=tty0 console=ttyS0,115200 myos.selftest=1 myos.poweroff=1 ---
  initrd /casper/initrd
}
GRUB

ISO="$OUT/myos-$MYOS_VERSION-amd64.iso"
grub-mkrescue -o "$ISO" "$STAGE" --compress=xz -volid "$MYOS_ISO_LABEL" 2>&1 | tail -3
( cd "$OUT" && sha256sum "$(basename "$ISO")" > "$(basename "$ISO").sha256" )
ls -lh "$ISO"; cat "$ISO.sha256"

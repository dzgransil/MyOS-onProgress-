#!/bin/bash
# Turn build/rootfs into a hybrid BIOS+UEFI ISO. Writes only under $BUILD_DIR.
# The previous ISO is replaced only after the new one is built and verified.
set -euo pipefail
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
myos_load_config
need_root
need_tools mksquashfs grub-mkrescue xorriso sha256sum md5sum findmnt mformat
[ -f "$RFS/.debootstrap-done" ] || die "no rootfs; run scripts/build-rootfs.sh first"
need_space_gb "$(dirname "$BUILD_DIR")" 3
mkdir -p "$OUT"
if findmnt -rn -o TARGET | awk -v b="$RFS/" 'index($0,b)==1' | grep -q .; then
  die "bind mounts still active under $RFS (interrupted build?). They can be released with: sudo umount -R -l $RFS/dev $RFS/proc $RFS/sys $RFS/run"
fi

STAGE_TMP="$BUILD_DIR/iso.tmp"; rm -rf "$STAGE_TMP"; mkdir -p "$STAGE_TMP/casper" "$STAGE_TMP/boot/grub"
KERNEL=$(find "$RFS/boot" -maxdepth 1 -name 'vmlinuz-*' | sort -V | tail -1); [ -n "$KERNEL" ] || die "no kernel in rootfs"
VER=${KERNEL##*/vmlinuz-}; [ -f "$RFS/boot/initrd.img-$VER" ] || die "no initrd for kernel $VER"
cp "$KERNEL" "$STAGE_TMP/casper/vmlinuz"; cp "$RFS/boot/initrd.img-$VER" "$STAGE_TMP/casper/initrd"

# Mountpoints ship as EMPTY directories (never excluded as directories).
for d in proc sys dev run tmp; do mkdir -p "$RFS/$d"; done; chmod 1777 "$RFS/tmp"
for d in proc sys dev run; do find "${RFS:?}/$d" -mindepth 1 -delete; done
info "mksquashfs ($MYOS_SQUASH_COMP)"
mksquashfs "$RFS" "$STAGE_TMP/casper/filesystem.squashfs" -comp "$MYOS_SQUASH_COMP" -noappend -quiet \
  -e boot/initrd.img* -e .debootstrap-done 2>&1 | grep -v xattr || true
[ -s "$STAGE_TMP/casper/filesystem.squashfs" ] || die "mksquashfs produced no output"
echo "$MYOS_NAME $MYOS_VERSION" > "$STAGE_TMP/.disk_info"

# Boot menu. Entry ORDER is relied on by tests/vm/boot_test.py (ENTRIES): keep in sync.
TEST_ARGS="console=tty0 console=ttyS0,115200 systemd.unit=multi-user.target systemd.mask=casper-md5check.service systemd.mask=serial-getty@ttyS0.service"
cat > "$STAGE_TMP/boot/grub/grub.cfg" <<GRUB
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
  linux /casper/vmlinuz boot=casper $TEST_ARGS myos.selftest=1 ---
  initrd /casper/initrd
}
menuentry "$MYOS_NAME $MYOS_VERSION (diagnostic: verbose boot on serial)" {
  linux /casper/vmlinuz boot=casper debug ignore_loglevel console=tty0 console=ttyS0,115200 systemd.log_level=debug systemd.log_target=console systemd.show_status=1 ---
  initrd /casper/initrd
}
menuentry "$MYOS_NAME $MYOS_VERSION (TEST FIXTURE: forces one self-test to fail)" {
  linux /casper/vmlinuz boot=casper $TEST_ARGS myos.selftest=1 myos.selftest.fail=net-gateway ---
  initrd /casper/initrd
}
menuentry "$MYOS_NAME $MYOS_VERSION (desktop test: Wayland shell on serial)" {
  linux /casper/vmlinuz boot=casper console=tty0 console=ttyS0,115200 systemd.show_status=1 systemd.mask=casper-md5check.service systemd.mask=serial-getty@ttyS0.service ---
  initrd /casper/initrd
}
GRUB

# casper's integrity list (verified by casper-md5check on normal boots)
( cd "$STAGE_TMP" && find . -type f ! -name md5sum.txt -print0 | sort -z | xargs -0 md5sum > md5sum.txt )

ISO_NAME="myos-$MYOS_VERSION-amd64.iso"; ISO_TMP="$OUT/.$ISO_NAME.partial"
grub-mkrescue -o "$ISO_TMP" "$STAGE_TMP" --compress=xz -volid "$MYOS_ISO_LABEL" >"$BUILD_DIR/grub-mkrescue.log" 2>&1 \
  || { tail -20 "$BUILD_DIR/grub-mkrescue.log"; rm -f "$ISO_TMP"; die "grub-mkrescue failed"; }

# Structure checks on the new image BEFORE it replaces anything.
info "verifying ISO structure"
LIST=$(xorriso -indev "$ISO_TMP" -find / -type f 2>/dev/null) || die "xorriso cannot read the new ISO"
for f in /casper/vmlinuz /casper/initrd /casper/filesystem.squashfs /boot/grub/grub.cfg /md5sum.txt; do
  grep -q "'$f'" <<<"$LIST" || { rm -f "$ISO_TMP"; die "ISO is missing $f"; }
done
grep -qi "efi" <<<"$LIST" || { rm -f "$ISO_TMP"; die "ISO has no EFI boot files"; }

mv -f "$ISO_TMP" "$OUT/$ISO_NAME"; rm -rf "$BUILD_DIR/iso"; mv "$STAGE_TMP" "$BUILD_DIR/iso"
( cd "$OUT" && sha256sum "$ISO_NAME" > "$ISO_NAME.sha256" && sha256sum -c "$ISO_NAME.sha256" )

# Build metadata: what exactly went into this image.
BI="$OUT/build-info.json"
export RFS MYOS_NAME MYOS_VERSION MYOS_BASE_SUITE
python3 - "$BI" "$OUT/$ISO_NAME" "$VER" <<'PY'
import json, subprocess, sys, os, hashlib, datetime
out, iso, kver = sys.argv[1:4]
rfs = os.environ["RFS"]
pk = subprocess.run(["dpkg-query", "--admindir", f"{rfs}/var/lib/dpkg", "-W", "-f", "${Package} ${Version}\n"],
                    capture_output=True, text=True).stdout.splitlines()
json.dump({"name": os.environ["MYOS_NAME"], "version": os.environ["MYOS_VERSION"],
           "base_suite": os.environ["MYOS_BASE_SUITE"], "kernel": kver,
           "iso": os.path.basename(iso), "iso_bytes": os.path.getsize(iso),
           "iso_sha256": hashlib.sha256(open(iso, "rb").read()).hexdigest(),
           "source_date_epoch": int(os.environ["SOURCE_DATE_EPOCH"]),
           "built_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds"),
           "bit_for_bit_reproducible": "NOT VERIFIED (package versions float with the mirror)",
           "package_count": len(pk), "packages": pk}, open(out, "w"), indent=1)
PY
ls -lh "$OUT/$ISO_NAME"; echo "metadata: $BI"

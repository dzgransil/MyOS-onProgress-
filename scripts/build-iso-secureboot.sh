#!/bin/bash
# Derive a Secure Boot capable ISO from the already-built plain ISO (M2.1).
#
#   sudo scripts/build-iso-secureboot.sh
#
# Input : build/out/myos-<ver>-amd64.iso          (never modified)
# Output: build/out/myos-<ver>-amd64-sb.iso (+ .sha256), build/out/build-info-sb.json
#
# What it does: replaces the ISO's EFI boot image (/efi.img) with one containing Canonical's
# Microsoft-signed shim + Canonical-signed GRUB, and keeps BIOS boot, the kernel (already signed by
# Canonical), the squashfs and the GRUB menu byte-for-byte identical. The result still boots on
# legacy BIOS and on UEFI with Secure Boot off. Writes only under $BUILD_DIR. Build host only.
set -euo pipefail
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
myos_load_config
need_root
need_tools xorriso mformat mmd mcopy mdir sbverify dpkg-deb apt-get sha256sum python3
need_space_gb "$(dirname "$BUILD_DIR")" 3

PLAIN="$OUT/myos-$MYOS_VERSION-amd64.iso"
SBISO="$OUT/myos-$MYOS_VERSION-amd64-sb.iso"
SB="$BUILD_DIR/sb"
[ -f "$PLAIN" ] || die "plain ISO not found: $PLAIN (run scripts/build-iso.sh first)"
if [ -f "$PLAIN.sha256" ]; then ( cd "$OUT" && sha256sum -c "$(basename "$PLAIN").sha256" >/dev/null ) \
  || die "plain ISO does not match its .sha256; rebuild it first"; fi

# 1. Fetch signed boot components (apt verifies repository signatures) and unpack WITHOUT installing.
rm -rf "$SB/debs" "$SB/x"; mkdir -p "$SB/debs" "$SB/x"
info "downloading shim-signed and grub-efi-amd64-signed"
( cd "$SB/debs" && apt-get download shim-signed grub-efi-amd64-signed 2>&1 | grep -E "^(Get|Fetched|E:)" || true )
ls "$SB"/debs/shim-signed_*.deb "$SB"/debs/grub-efi-amd64-signed_*.deb >/dev/null 2>&1 \
  || die "could not download the signed packages (needs access to the Ubuntu archive; try: sudo apt-get update)"
for d in "$SB"/debs/*.deb; do dpkg-deb -x "$d" "$SB/x"; done
SHIM="$SB/x/usr/lib/shim/shimx64.efi.signed.latest"
GRUB="$SB/x/usr/lib/grub/x86_64-efi-signed/grubx64.efi.signed"
MM="$SB/x/usr/lib/shim/mmx64.efi"
for f in "$SHIM" "$GRUB" "$MM"; do [ -s "$f" ] || die "missing component: $f"; done

# 2. Verify who signed each link of the chain (offline). Refuse to build on any surprise.
signer() { sbverify --list "$1" 2>&1 | grep -c "$2" || true; }
info "verifying signer identities"
xorriso -osirrox on -indev "$PLAIN" -extract /casper/vmlinuz "$SB/vmlinuz" >/dev/null 2>&1 || die "cannot extract kernel from ISO"
[ "$(signer "$SHIM" 'Microsoft Corporation UEFI CA')" -ge 1 ] || die "shim is not signed by the Microsoft UEFI CA"
[ "$(signer "$GRUB" 'Canonical Ltd. Secure Boot Signing')" -ge 1 ] || die "GRUB is not signed by Canonical"
[ "$(signer "$SB/vmlinuz" 'Canonical Ltd. Secure Boot Signing')" -ge 1 ] || die "kernel in the ISO is not signed by Canonical"
echo "  shim: Microsoft UEFI CA 2011 | grub, kernel: Canonical Secure Boot Signing"

# 3. Build the new EFI system image (FAT16, 8 MiB) with mtools; no loop mounts, no root-only tricks.
IMG="$SB/efi.img"; rm -f "$IMG"; truncate -s 8M "$IMG"
mformat -i "$IMG" -C -t 32 -h 16 -s 32 -v MYOSEFI ::
mmd -i "$IMG" ::/EFI ::/EFI/BOOT ::/EFI/ubuntu ::/boot ::/boot/grub
mcopy -i "$IMG" "$SHIM" ::/EFI/BOOT/BOOTX64.EFI
mcopy -i "$IMG" "$GRUB" ::/EFI/BOOT/grubx64.efi
mcopy -i "$IMG" "$MM"   ::/EFI/BOOT/mmx64.efi
# fbx64.efi (shim's fallback loader) is deliberately NOT copied: when shim runs from the removable-media path it
# starts fbx64 first, which tries to create boot entries and then RESETS the machine, so the ISO never reaches GRUB.
# Canonical's signed GRUB hard-codes prefix=/EFI/ubuntu on the device it was loaded from. Found by interrogating GRUB's
# prompt: booted from optical media its device is the ISO9660 filesystem (cd0), NOT the FAT ESP image, so the stub must exist
# in BOTH places (ISO9660 /EFI/ubuntu/grub.cfg for optical boot, ESP copy for USB/disk boot). This stub finds the
# ISO filesystem and hands over to the unchanged menu in /boot/grub/grub.cfg. Signed GRUB cannot insmod
# extra modules under Secure Boot, so the stub sticks to built-in commands.
cat > "$SB/stub.cfg" <<'EOF'
search --no-floppy --set=root --file /casper/vmlinuz
set prefix=($root)/boot/grub
configfile ($root)/boot/grub/grub.cfg
EOF
for p in ::/EFI/ubuntu/grub.cfg ::/EFI/BOOT/grub.cfg ::/boot/grub/grub.cfg; do mcopy -i "$IMG" "$SB/stub.cfg" "$p"; done
mdir -i "$IMG" -/ -b :: | sed 's/^/  efi.img: /'

# 4. Write a new ISO: everything from the plain ISO kept, only /efi.img replaced. Built to a temp name.
TMP="$OUT/.myos-sb.partial"; rm -f "$TMP"
info "writing Secure Boot ISO"
# NOTE: '-boot_image any keep' is deliberately NOT used. It preserves the OLD El Torito sizes and GPT layout, so the
# 8 MiB EFI image would be truncated to the old 2.9 MiB. Declaring both boot images explicitly (mirroring what
# grub-mkrescue used: see `xorriso -indev ISO -report_el_torito as_mkisofs`) recomputes size and ESP partition.
xorriso -indev "$PLAIN" -outdev "$TMP" \
  -map "$IMG" /efi.img \
  -map "$SB/stub.cfg" /EFI/ubuntu/grub.cfg \
  -boot_image grub bin_path=/boot/grub/i386-pc/eltorito.img \
  -boot_image grub grub2_mbr="--interval:local_fs:0s-15s:zero_mbrpt,zero_gpt,zero_apm:$PLAIN" \
  -boot_image any next \
  -boot_image any efi_path=/efi.img \
  -boot_image any efi_boot_part=--efi-boot-image \
  -boot_image any cat_path=/boot.catalog \
  -boot_image any partition_offset=0 -boot_image any partition_cyl_align=off \
  -boot_image any appended_part_as=gpt \
  -commit >"$SB/xorriso.log" 2>&1 \
  || { tail -15 "$SB/xorriso.log"; rm -f "$TMP"; die "xorriso failed"; }

# 5. Verify the NEW ISO before it is published.
info "verifying result"
xorriso -indev "$TMP" -report_el_torito plain 2>/dev/null | grep -E "El Torito (boot img|catalog)|BIOS|UEFI" | sed 's/^/  /' || true
xorriso -osirrox on -indev "$TMP" -extract /efi.img "$SB/check-efi.img" >/dev/null 2>&1 || { rm -f "$TMP"; die "cannot read /efi.img back"; }
cmp -s "$IMG" "$SB/check-efi.img" || { rm -f "$TMP"; die "/efi.img in the new ISO differs from the image built"; }
for f in /casper/filesystem.squashfs /casper/vmlinuz /casper/initrd /boot/grub/grub.cfg /boot/grub/i386-pc/eltorito.img; do
  a=$(xorriso -indev "$PLAIN" -find "$f" -exec report_lba 2>/dev/null | head -1 | wc -c)
  [ "$a" -gt 0 ] && xorriso -indev "$TMP" -find "$f" -exec report_lba >/dev/null 2>&1 || { rm -f "$TMP"; die "new ISO is missing $f"; }
done
ET=$(xorriso -indev "$TMP" -report_el_torito plain 2>/dev/null)
grep -q "BIOS" <<<"$ET" || { rm -f "$TMP"; die "new ISO lost its legacy BIOS boot entry"; }
grep -q "UEFI" <<<"$ET" || { rm -f "$TMP"; die "new ISO lost its UEFI boot entry"; }
# the appended GPT/ESP partition (what UEFI firmware reads) must carry the new image too
python3 "$(dirname "$0")/../tests/vm/check_esp.py" "$TMP" >"$SB/esp-check.txt" 2>&1 \
  || { cat "$SB/esp-check.txt"; rm -f "$TMP"; die "ESP partition check failed"; }
sed 's/^/  /' "$SB/esp-check.txt"

mv -f "$TMP" "$SBISO"
( cd "$OUT" && sha256sum "$(basename "$SBISO")" > "$(basename "$SBISO").sha256" && sha256sum -c "$(basename "$SBISO").sha256" )
python3 - "$OUT/build-info-sb.json" "$SBISO" "$SB/debs" <<'PY'
import json, sys, os, glob, subprocess, hashlib, datetime
out, iso, debs = sys.argv[1:4]
ver = lambda p: subprocess.run(["dpkg-deb", "-f", p, "Version"], capture_output=True, text=True).stdout.strip()
json.dump({"iso": os.path.basename(iso), "iso_bytes": os.path.getsize(iso),
           "iso_sha256": hashlib.sha256(open(iso, "rb").read()).hexdigest(),
           "shim_signed": ver(glob.glob(f"{debs}/shim-signed_*.deb")[0]),
           "grub_efi_amd64_signed": ver(glob.glob(f"{debs}/grub-efi-amd64-signed_*.deb")[0]),
           "derived_from": os.path.basename(iso).replace("-sb", ""),
           "built_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds"),
           "note": "Secure Boot chain verified by signer name only; not by a Secure Boot VM test unless tests/vm/secureboot_test.py was run"},
          open(out, "w"), indent=1)
PY
ls -lh "$SBISO"; echo "metadata: $OUT/build-info-sb.json"
